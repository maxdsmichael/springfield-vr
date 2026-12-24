extends Node3D
## Street architecture, drawn once at boot. Collision belongs to the town.

const Batch = preload("res://town/exteriors/batch.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Flora := preload("res://town/flora/flora.gd")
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
# For the fire: the houses are sided with boards, and everything else has walls that do not burn.
const WALLED := {"house": &"wood", "flanders": &"wood", "king-toots": &"brick", "moes": &"brick"}
const METAL_FRAMES := ["office", "warehouse", "plant", "plant-office", "school", "school-commons"]
# Hand-made houses pick their pitch. The rest draw one between the two in the grammar.
const PITCH := {"flanders": 32.0, "milhouse": 30.0}

var paint := StandardMaterial3D.new()
var lights := preload("res://town/lights/windows.gd").new()
var kindling: Node3D                  # wants to know what every face is made of (town/kindling.gd)
var chimneys: Array[Vector3] = []     # the top of each stack
var ridges: Array[Vector3] = []       # the far end of each roof ridge
var _cuts := {}
var _holes: Array[Rect2] = []
var _shell: Batch
var _detail: Batch
var _rng := RandomNumberGenerator.new()
var _wall: Color
var _roof: Color
var _line: Color    # painted lines and edges: the roof darkened on a house, INK elsewhere
var _kind: String
var _shop := 0      # which business a plain shop lot is, index into SHOPS
var _style := 0     # which storefront construction that shop uses
var _spout: float = INF   # downspout x in the current facade's frame, INF elsewhere
var _walls := &"plaster"  # what its walls are made of, and its window frames (_of)
var _frames := &"wood"
var _green: Flora.Planter    # what grows is planted with the rest of the street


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
	_green = app.green if app.get("green") else Flora.Planter.new()
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.id == "home":
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = []
		blocks[lot.block].append(lot)
	for block in blocks:
		_shell = Batch.new()
		_detail = Batch.new()
		for lot: Dictionary in blocks[block]:
			lights.lot(lot)
			_shell.lot = lot.id
			_detail.lot = lot.id
			_walls = WALLED.get(lot.kind, &"plaster")
			_frames = &"metal" if lot.kind in METAL_FRAMES else &"wood"
			_of(_walls)
			_build(lot)
		if app.get("terrain"):
			_shell.frame = Transform3D.IDENTITY
			_shell.eave = INF
			_of(&"")
			app.terrain.foundations(_shell, blocks[block])
		_shell.bake(self, "Buildings " + str(block), finish, 0)
		_detail.bake(self, "Trim " + str(block), finish, 128)
		if kindling:
			kindling.take([_shell, _detail])
	_shell = null
	_detail = null
	_cuts.clear()
	lights.finish(paint)


# What the next faces of the building are made of, for the fire. Gives back what it was.
func _of(stuff: StringName) -> StringName:
	_detail.of(stuff)
	return _shell.of(stuff)


# A script with its own named paints builds the next part.
func _by(maker: Object) -> Object:
	_shell.paints = Batch.Paints.of(maker.get_script())
	_detail.paints = _shell.paints
	return maker


func _by_us() -> void:
	_shell.paints = {}
	_detail.paints = {}
	_of(_walls)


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
		_by(LANDMARKS[lot.id].new()).build(_shell, _detail, lights, lot)
		_by_us()
		_shell.frame = Transform3D(Basis.IDENTITY, center)
		_detail.frame = _shell.frame
		_drain(lot.outlet - center, h)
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
			_by(FRONTS[_kind].new()).build(_shell, _detail, lights, span + inset * 2, h)
			_by_us()
			continue
		if is_front and _kind in ["flanders", "milhouse"]:
			_by(preload("res://town/fronts/neighbors.gd").new()).build(_shell, _detail, lights,
					span + inset*2, h, _kind == "flanders", self)
			_by_us()
			continue
		if is_front and _kind in ["moes", "king-toots"]:
			var shopfront := preload("res://town/fronts/tavern.gd") if _kind == "moes" else preload("res://town/fronts/king_toots.gd")
			_by(shopfront.new()).build(_shell, _detail, lights, span + .12, h, _window_cuts(lot.id), door)
			_by_us()
			continue
		_holes.clear()
		if lot.special:
			_room_side(lot.id, span + inset * 2, h, opening, door)
			continue
		_facade(span, h, opening, is_front, door, house)
		if is_front and _kind != "plant-office":
			_shell.frame.origin.x += door
			_detail.frame = _shell.frame
			if house:
				# Drawn from the name, so the choices that follow stay as they were.
				_porch(Grammar.porch_style(str(lot.id), h), h)
			elif _kind == "shop":
				_storefront(span)
	_shell.frame = Transform3D(Basis.IDENTITY, center)
	_detail.frame = _shell.frame
	if house or _kind == "mansion":
		_pitched(w, h, d, Grammar.FACE if lot.special and house else 0.0)
	else:
		_flat(w, h, d)
	_drain(lot.outlet - center, h)
	if _kind == "school":
		_of(&"")   # a room with solids of its own
		preload("res://town/opening/music.gd").new().build(_shell, _detail, self, paint)
	if _kind == "plant":
		for x in [-11.0, 20.0]:
			_tower(Vector3(x, 0, -36))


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
	_of(&"")
	_shell.pierced(0, h * .5, .022, span, h, _wall.darkened(.46), cuts)
	_of(_walls)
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
			_by(preload("res://town/fronts/tavern.gd").new()).side_light(_shell, _detail, lights, hole)
			_by_us()
			continue
		lights.clear(_shell.frame, center.x, center.y, r.size.x, r.size.y, center.z)
		_of(_frames)
		_surround(hole, true)
	_of(_walls)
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
				_boats()
			Vector3.LEFT:
				_holes.append(Rect2(-1.6, -.1, 7.6, h + .2))   # the school stands against this part
	if id == "flanders":
		# The bedroom storey sits above the playable ground floor.
		for i in 3:
			_window((i - 1) * span * .292, 4.15, 1.36, 1.29, true)
	if id == "plant-office" and _shell.frame.basis.z == Vector3.FORWARD and _holes.is_empty():
		_sign("EXECUTIVE OFFICE", 0, 3, 5, 0.78, _roof, CREAM)
	_skin(span, h, opening, door)


# The wing's paper boats, painted high enough for Oak Avenue to see them over the yard fence.
func _boats() -> void:
	for i in 19:
		var x := -2.6 + i * .43
		_detail.face(Vector3(x, 1.86, .02), Vector3(x + .43, 1.86, .02),
				Vector3(x + .43, 2.26 + .07 * sin(i + 1.0), .02), Color("4f8c94"), Vector3(x, 2.26 + .07 * sin(i), .02))
	for boat: Array in [[-1.3, 1.0, "e8b23a"], [1.55, 1.3, "e06754"], [4.35, 1.08, "3f6fa8"]]:
		var at := Vector3(boat[0], 2.16, .026)
		var s: float = boat[1]
		var tint := Color(boat[2])
		_detail.face(at + Vector3(-.38, 0, 0) * s, at + Vector3(.38, 0, 0) * s, at + Vector3(.72, .36, 0) * s,
				tint, at + Vector3(-.72, .36, 0) * s)
		_detail.face(at + Vector3(-.36, .36, 0) * s, at + Vector3(0, .36, 0) * s, at + Vector3(0, .84, 0) * s, tint.lightened(.3))
		_detail.face(at + Vector3(0, .36, 0) * s, at + Vector3(.36, .36, 0) * s, at + Vector3(0, .84, 0) * s, tint.darkened(.18))


func _skin(span: float, h: float, opening: bool, door: float) -> void:
	if opening:
		_holes.append(Rect2(door - 1, 0, 2, 2.3))
	_shell.pierced(0, h * .5, 0, span, h, _wall, _holes)
	_of(&"concrete")
	_shell.pierced(0, .17, .012, span, .34, _wall.darkened(.32), _holes)
	_of(_walls)
	_detail.pierced(0, .35, .017, span, .03, _line, _holes)
	if _kind not in Grammar.HOMES:
		# A house has real eaves to shade the top of its wall.
		_shell.pierced(0, h - .12, .018, span, .24, _wall.darkened(.24), _holes)
	for side in [-1, 1]:
		_detail.pierced(side * (span / 2 - .09), h / 2, .024, .18, h, _wall.darkened(.16), _holes)


func _facade(span: float, h: float, opening: bool, street: bool, door: float, house: bool) -> void:
	if _kind in PLAIN:
		_cornice(span, h)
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
			_window(x, y, width, 1.73 if shop else 1.28, house)
	if street or (opening and _kind != "plant"):
		_entry(door, opening, span)
	_skin(span, h, opening, door)


# A recessed light, not a blue plate. The original goods were drawn on
# the street side of the window. Put the entire display behind the glass.
func _window(x: float, y: float, w: float, h: float, house: bool, display := false) -> void:
	var hole := Rect2(x - w / 2 + .11, y - h / 2 + .11, w - .22, h - .22)
	_holes.append(hole)
	_of(_frames)
	var shop := display and _kind == "shop" and w > 1.1
	var depth := 1.26 if shop else minf(1.06, w * .68)
	lights.recess(_shell.frame, x, y, hole.size.x, hole.size.y, .027, depth, shop, _shop == 0)
	_surround(hole, false)
	if house:
		for side in [-1, 1]:
			var sx: float = x + side * (w / 2 + .137)
			_detail.panel(sx, y, .039, .28, h, _roof)
			for i in 5:
				_detail.panel(sx, y + (i - 2) * .21, .048, .21, .033, _roof.darkened(.3))
	if shop:
		var base := _detail.frame
		_detail.frame = base.translated_local(Vector3.FORWARD * .45)
		_of(&"")   # behind the glass
		_display(x, y, w, h)
		_detail.frame = base
	_of(_walls)
	if not shop and (_kind == "apartment" or (_kind == "shop" and y > 2.6)):
		_shell.box(Vector3(x, y + h / 2 + .065, .025), Vector3(w + .26, .15, .09),
				_wall.darkened(.28))


func _surround(hole: Rect2, real_room: bool) -> void:
	var x := hole.get_center().x
	var y := hole.get_center().y
	var w := hole.size.x
	var h := hole.size.y
	var slim := real_room or _kind in Grammar.HOMES
	var rim := Grammar.trim(_roof) if slim else INK
	var ledge := METAL.lightened(.3) if _kind in ["plant", "plant-office"] else CREAM
	# The two neighbours have dark sashes in front, as number 742 does, so their other sides match.
	var sash := rim if _kind in PITCH else ledge
	var border := Grammar.RING if slim else .11
	for side: float in [-1.0, 1.0]:
		_shell.panel(x + side * (w + border) / 2, y, .032, border, h, rim)
		_shell.panel(x, y + side * (h + border) / 2, .032, w + 2 * border, border, rim)
		_shell.panel(x + side * (w + .061) / 2, y, .045, .061, h, sash)
		_shell.panel(x, y + side * (h + .061) / 2, .045, w + .122, .061, sash)
	var sill := .17 if real_room else .35
	_detail.box(Vector3(x, hole.position.y - .088, .072), Vector3(w + sill, .085, .18), ledge)
	if real_room:
		# The office, homes and classroom own their interior mullions.
		return
	_detail.box(Vector3(x, y, .056), Vector3(.046, h, .045), rim)
	_detail.box(Vector3(x, y + h * .16, .063), Vector3(w, .046, .048), rim)


func _entry(x: float, opening: bool, span := 0.0) -> void:
	lights.entry(_shell.frame, x, opening)
	_of(_frames)
	if _kind == "house":
		_front_door(x)
		_of(_walls)
		return
	var half := 1.0 if opening else 0.57
	for side in [-1, 1]:
		_detail.box(Vector3(x + side * (half + 0.07), 1.15, 0.059),
				Vector3(0.14, 2.3, 0.13), _roof)
	_shell.box(Vector3(x, 2.387, 0.067), Vector3(2 * half + 0.34, 0.16, 0.15), _roof)
	if not opening:
		var cut := Rect2(x - .33, 1.4, .66, .58)
		_holes.append(cut)
		_shell.pierced(x, 1.15, .045, half * 2, 2.3, INK, [cut])
		_shell.pierced(x, 1.13, .054, half * 2 - .08, 2.24, _roof.lightened(.19), [cut])
		_detail.pierced(x, 1.69, .07, .76, .68, CREAM, [cut])
		# A painted room would stand in the wing's real kitchen.
		lights.recess(_shell.frame, x, 1.69, .66, .58, .063, .04 if _kind == "school-commons" else .76)
		_detail.panel(x, 0.64, 0.07, 0.76, 0.92, _roof)
		_detail.box(Vector3(x + 0.43, 1.05, 0.1), Vector3(0.085, 0.085, 0.12), GOLD)
	_of(&"metal")
	_detail.box(Vector3(x - half - 0.32, 1.98, 0.08), Vector3(0.18, 0.32, 0.18), INK)
	_detail.box(Vector3(x - half - 0.32, 1.98, 0.125), Vector3(0.19, 0.22, 0.17), CREAM)
	_of(_walls)
	if _kind != "shop" or opening:
		return
	_of(_frames)
	var transom := Rect2(x - .58, 2.47, 1.16, .36)
	_holes.append(transom)
	_shell.pierced(x, 2.65, .04, 1.3, .5, CREAM, [transom])
	_detail.panel(x, 2.65, .063, .05, .36, INK)
	lights.recess(_shell.frame, x, 2.65, 1.16, .36, .028, .79)
	_of(_walls)
	if _style == 2 and span > 2 * (absf(x) + half + 1.4):
		_blade(x + half + 0.78)


# The same door as the houses you can enter, painted shut.
func _front_door(x: float) -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var case: float = Grammar.CASING
	var leaf := _roof.lightened(.19)
	for side in [-1, 1]:
		_detail.box(Vector3(x + side * (half + case / 2), tall / 2, .059), Vector3(case, tall, .13), _line)
	_shell.box(Vector3(x, tall + .05, .067), Vector3(2 * half + 2 * case + .06, .1, .15), _line)
	var pane := Rect2(x - .33, 1.29, .66, .58)
	_holes.append(pane)
	_shell.pierced(x, tall / 2, .045, half * 2, tall, _line, [pane])
	_shell.pierced(x, tall / 2 - .01, .054, half * 2 - .05, tall - .03, leaf, [pane])
	_detail.pierced(x, 1.58, .07, .76, .68, CREAM, [pane])
	lights.recess(_shell.frame, x, 1.58, .66, .58, .063, .76)
	_detail.panel(x, .64, .07, .76, .86, _roof)
	_detail.box(Vector3(x + half - .1, 1.05, .1), Vector3(.075, .075, .12), GOLD)
	# The lamp hangs where the night light expects it.
	_of(&"metal")
	_detail.box(Vector3(x - .89, 1.98, .08), Vector3(.18, .32, .18), _line)
	_detail.box(Vector3(x - .89, 1.98, .125), Vector3(.19, .22, .17), CREAM)


# A wordless hung sign at a right angle to the wall, read along the street.
func _blade(x: float) -> void:
	var trim := Color(SHOP_TRIM[_shop])
	var at := Vector3(x, 2.96, 0.0)
	_of(&"metal")
	_bar(at, at + Vector3(0, 0, 0.46), 0.027, INK)
	_bar(Vector3(x, 2.72, 0.0), at + Vector3(0, -0.03, 0.38), 0.022, INK)
	for z in [0.13, 0.36]:
		_detail.box(Vector3(x, 2.89, z), Vector3(0.024, 0.14, 0.024), INK)
	_detail.box(Vector3(x, 2.58, 0.245), Vector3(0.05, 0.5, 0.42), trim)
	_detail.box(Vector3(x, 2.58, 0.245), Vector3(0.07, 0.28, 0.22), Color(SHOP_PANE[_shop]))
	_of(_walls)


func _shutter(x: float, w: float) -> void:
	_of(&"sheet_metal")
	_shell.panel(x, 1.25, 0.034, w, 2.5, INK)
	_shell.panel(x, 1.2, 0.05, w - 0.13, 2.4, METAL)
	for i in 12:
		_detail.panel(x, i * 0.2 + 0.1, 0.06, w - 0.15, 0.027, METAL.lightened(0.25))
	_of(_walls)


func _sign(words: String, x: float, y: float, width: float, height: float,
		background: Color, letters: Color, z := 0.32) -> void:
	lights.signboard(_shell.frame, words, x, y, width, height, background, letters, z)
	var depth := z + 0.01 if z < 1.0 else 0.08
	var was := _of(&"metal")
	_shell.box(Vector3(x, y, z - 0.5 * depth), Vector3(width, height, depth), INK)
	_shell.panel(x, y, z + 0.012, width - 0.08, height - 0.08, background)
	_detail.lettering(words, Vector3(x, y, z + 0.027), width * 0.89, height * 0.69, letters)
	_of(was)


# Every porch has the same beam and two posts. Only the roof on them changes from house to house.
func _porch(style: int, h: float) -> void:
	var base := _shell.frame
	var under: float = Grammar.PORCH_UNDER
	var reach: float = Grammar.PORCH_SHORT
	var half: float = Grammar.PORCH_WIDE / 2
	var eave: float = Grammar.PORCH_EAVE
	Grammar.posts(_shell, Grammar.porch_posts(_kind), reach - Grammar.POST / 2, under, _line)
	# Two floors: stay below the bedroom sill. One floor: a gable runs on into the main roof and a hip
	# stops at the gutter, but a plain slope has to tuck under it.
	var room := Grammar.porch_room(h)
	var slope := tan(deg_to_rad(Grammar.PITCH_PORCH))
	if roundi(h / 3.15) > 1:
		slope = minf(slope, room / (half + eave))
	elif style == 2:
		slope = Grammar.low_hip(2 * (half + eave), h)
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
func _storefront(span: float) -> void:
	var trim := Color(SHOP_TRIM[_shop])
	_sign(SHOPS[_shop], 0, 3.36, minf(6, span - 1.9), 0.84, _roof, CREAM)
	_of(&"wood")
	_shell.box(Vector3(0, 3.33, 0.03), Vector3(span - 1.0, 0.98, 0.06), _wall.darkened(0.14))
	for side in [-1, 1]:
		var px: float = side * (span / 2 - 0.42)
		_shell.box(Vector3(px, 1.97, 0.03), Vector3(0.34, 3.94, 0.1), trim.darkened(0.25))
	var ha := span / 2 - 0.75
	if _style == 0:
		_awning(ha, trim)
	elif _style == 1:
		_canopy(ha, trim)
	else:
		# No awning: a moulded ledge closes the storefront below the fascia.
		_shell.box(Vector3(0, 3.0, 0.05), Vector3(ha * 2 + 0.3, 0.12, 0.14), trim.darkened(0.25))
		for i in range(-2, 3):
			if absf(i * ha * 0.45 - _spout) < 0.3:
				continue
			_detail.box(Vector3(i * ha * 0.45, 2.88, 0.04), Vector3(0.12, 0.14, 0.09), trim)
	_of(_walls)


# A striped fabric awning with closed ends, an underside and folding arms.
func _awning(ha: float, trim: Color) -> void:
	_shell.box(Vector3(0, 2.9, 0.05), Vector3(ha * 2 + 0.24, 0.12, 0.1), trim.darkened(0.35))
	_of(&"cloth")
	var stripes := maxi(4, ceili(ha * 4))
	var dx := ha * 2 / stripes
	for i in stripes:
		var a := Vector3(i * dx - ha, 2.88, 0)
		var b := a + Vector3(0, -0.34, 0.89)
		var step := Vector3(dx, 0, 0)
		var color := CREAM if i % 2 == 0 else trim
		_shell.face(a, b, b + step, color, a + step)
		_shell.face(a, a + step, b + step, color, b)
		_shell.panel(b.x + dx / 2, b.y - 0.072, b.z, dx, 0.145, color)
	var under := trim.darkened(0.45)
	var lip := Vector3(0, -0.015, 0)
	_shell.face(Vector3(-ha, 2.54, 0.885) + lip, Vector3(-ha, 2.88, 0) + lip,
			Vector3(ha, 2.88, 0) + lip, under, Vector3(ha, 2.54, 0.885) + lip)
	for side in [-1.0, 1.0]:
		var wall := Vector3(side * ha, 2.88, 0)
		var out := Vector3(side * ha, 2.54, 0.89)
		var drop := Vector3(side * ha, 2.395, 0.89)
		var foot := Vector3(side * ha, 2.395, 0)
		if side > 0:
			_shell.face(wall, out, drop, under, foot)
		else:
			_shell.face(wall, foot, drop, under, out)
	_of(&"metal")
	var arms := maxi(2, ceili(ha / 1.3))
	for i in arms:
		var ax := lerpf(-ha + 0.15, ha - 0.15, i / float(arms - 1))
		if absf(ax - _spout) < 0.3 or absf(ax) < 0.95:
			continue
		_bar(Vector3(ax, 2.845, 0.02), Vector3(ax, 2.53, 0.85), 0.022, INK)


# A rigid slab canopy on tie rods, above the transom light.
func _canopy(ha: float, trim: Color) -> void:
	var was := _of(&"wood")
	_shell.box(Vector3(0, 2.92, 0.44), Vector3(ha * 2, 0.08, 0.95), TIMBER)
	_shell.box(Vector3(0, 2.78, 0.89), Vector3(ha * 2, 0.36, 0.06), trim)
	_detail.panel(0, 2.66, 0.922, ha * 2 - 0.1, 0.05, trim.darkened(0.4))
	_of(&"metal")
	var rods := maxi(2, ceili(ha / 1.5))
	for i in rods:
		var hx := lerpf(-ha + 0.2, ha - 0.2, i / float(rods - 1))
		# Stay clear of the downspout and of the sign hung on the fascia.
		if absf(hx - _spout) < 0.3 or absf(hx) < minf(6, ha * 2 - 0.4) / 2 + 0.25:
			continue
		_bar(Vector3(hx, 3.56, 0.02), Vector3(hx, 2.97, 0.8), 0.022, METAL)
	_of(was)


# A projecting cap on close brackets crowns every plain street building.
func _cornice(span: float, h: float) -> void:
	var cap := _wall.darkened(0.38)
	_shell.box(Vector3(0, h - 0.27, 0.055), Vector3(span - 0.04, 0.1, 0.13), cap)
	_detail.panel(0, h - 0.345, 0.02, span - 0.1, 0.035, INK)
	if _kind == "warehouse":
		return
	var step := 0.62 if _kind == "office" else (1.6 if _kind == "apartment" else 1.15)
	var size := Vector3(0.09, 0.12, 0.1) if _kind == "office" else Vector3(0.16, 0.2, 0.11)
	var n := maxi(2, floori((span - 1.0) / step))
	for i in n + 1:
		var bx := (i - n * 0.5) * step
		if absf(bx - _spout) < 0.4 or absf(bx) > span / 2 - 0.45:
			continue
		_detail.box(Vector3(bx, h - 0.32 - size.y / 2 + 0.01, 0.045), size, cap)


# A thin square strut between two points, capped at both ends.
func _bar(a: Vector3, b: Vector3, r: float, tint: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	var p := x * r
	for i in 4:
		var q := x.rotated(y, TAU * (i + 1) / 4) * r
		_detail.face(a + p, a + q, b + q, tint, b + p)
		_detail.face(b, b + p, b + q, tint)
		_detail.face(a, a + q, a + p, tint)
		p = q


# An eight-sided puck facing out of the facade, rim running back.
func _disc(at: Vector3, r: float, depth: float, tint: Color) -> void:
	var back := Vector3(0, 0, -depth)
	var p := Vector3(r, 0, 0)
	for i in 8:
		var angle := TAU * (i + 1) / 8
		var q := Vector3(cos(angle) * r, sin(angle) * r, 0)
		_detail.face(at, at + p, at + q, tint)
		if depth > 0.0:
			_detail.face(at + p + back, at + q + back, at + q, tint, at + p)
		p = q


# A display board on two legs standing on the deck below it.
func _shelf(x: float, y: float, w: float, tint: Color) -> void:
	_detail.box(Vector3(x, y, 0.13), Vector3(w, 0.05, 0.13), tint)
	for side in [-1, 1]:
		_detail.box(Vector3(x + side * (w / 2 - 0.05), y - 0.21, 0.13),
				Vector3(0.05, 0.42, 0.1), tint)


# Rounded rolls can be seen from the side when the player leans in.
func _bagel(center: Vector3, radius: float, tilt: float, tint: Color) -> void:
	var base := _detail.frame
	_detail.frame = base * Transform3D(Basis(Vector3.RIGHT, tilt), center)
	var rise := Vector3.BACK * radius * .345
	var p := Vector3.RIGHT * radius
	for j in 12:
		var angle := TAU * (j + 1) / 12
		var q := Vector3(cos(angle), sin(angle) * .92, 0) * radius
		var a := p * .63 + rise
		var b := q * .63 + rise
		var lower_a := p * .93 - rise * .67
		var lower_b := q * .93 - rise * .67
		var lip_a := p * .93 + rise * .67
		var lip_b := q * .93 + rise * .67
		_detail.face(lower_a, lower_b, lip_b, tint.darkened(.11), lip_a)
		_detail.face(lip_a, lip_b, b, tint, a)
		_detail.face(a, b, q * .19, tint.darkened(.21), p * .19)
		_detail.face(lower_b, lower_a, a - 2 * rise, tint.darkened(.15), b - 2 * rise)
		_detail.face(b - 2 * rise, a - 2 * rise, p * .19, tint.darkened(.36), q * .19)
		# A narrow warm rim under the display lamp goes out with the block.
		if j < 5 or (tilt < -1.0 and j >= 7):
			var offset := rise * .13
			lights.highlight(_detail.frame, lip_a + offset, lip_b + offset,
					b + offset, a + offset, tint.darkened(.43))
		p = q
	_detail.frame = base


# Each shop displays the stock named on its sign.
func _display(x: float, y: float, w: float, h: float) -> void:
	var deck := y - h / 2 + 0.15
	var trim := Color(SHOP_TRIM[_shop])
	var pane := Color(SHOP_PANE[_shop])
	_detail.box(Vector3(x, deck - 0.05, 0.145), Vector3(w - 0.3, 0.1, .28 if _shop == 0 else .15), TIMBER)
	var wide := w >= 1.9
	match _shop:
		0:
			_shelf(x, deck + .42, w - .53, trim)
			_detail.box(Vector3(x, deck + .448, .064), Vector3(w - .50, .046, .036), GOLD)
			var count := maxi(2, floori((w - .6) / .285))
			var pitch := (w - .58) / count
			var pattern := hash(_detail.frame * Vector3(x, y, 0))
			for i in count:
				var seed_value := (pattern >> i) & 7
				var radius := minf(pitch * .42, .097 + seed_value * .0026)
				var bx := x + (i - (count - 1) * .5) * pitch
				var crust := Color("ffcd78").darkened(.026 * seed_value)
				if i != posmod(pattern, count):
					var lean := -.14 - .034 * seed_value
					_bagel(Vector3(bx,deck + .445 + radius * .91,.112),radius,lean,crust)
				if i % 2 == 0:
					var stack := 2 + seed_value % 3
					for j in stack:
						var top := j == stack - 1
						var at := Vector3(bx + (.014 if top else 0),deck + (.345 + j * .69) * radius,.13)
						_bagel(at, radius, -1.47 if top else -PI/2, crust.lightened(.04 * j))
		1:  # tyres standing on the deck and a tin of oil
			for side in ([-1.0, 1.0] if wide else [0.0]):
				var tx: float = x + side * 0.45
				_disc(Vector3(tx, deck + 0.3, 0.21), 0.3, 0.14, INK)
				_disc(Vector3(tx, deck + 0.3, 0.216), 0.11, 0.012, METAL)
			if wide:
				_detail.box(Vector3(x, deck + 0.14, 0.13), Vector3(0.17, 0.28, 0.14), trim)
				_detail.box(Vector3(x, deck + 0.3, 0.13), Vector3(0.07, 0.05, 0.07), METAL)
		2:  # a rack of sleeves and the week's record on a stand
			var rx := x - (w / 2 - 0.45 if wide else 0.26)
			for i in 4:
				var tone := pane if i % 2 == 0 else trim.lightened(0.15 * i)
				_detail.box(Vector3(rx + i * 0.17, deck + 0.2, 0.1 + i * 0.03),
						Vector3(0.34, 0.34, 0.02), tone)
			if wide:
				var px := x + w / 2 - 0.6
				_detail.box(Vector3(px, deck + 0.17, 0.11), Vector3(0.1, 0.34, 0.07), TIMBER)
				_disc(Vector3(px, deck + 0.24, 0.165), 0.24, 0.025, INK)
				_disc(Vector3(px, deck + 0.24, 0.172), 0.08, 0.009, GOLD)
		3:  # shelved spines, tall and short runs
			_shelf(x, deck + 0.44, w - 0.5, trim.darkened(0.2))
			for tier in 2:
				var count := int((w - 0.7) / 0.13)
				for i in count:
					var bx := x + (i + 0.5 - count * 0.5) * 0.13
					var tall := 0.2 + 0.08 * _rng.randf()
					var tone := Color(WALLS[(i + tier) % 8]).darkened(0.25)
					_detail.box(Vector3(bx, deck + tier * 0.46 + tall / 2, 0.13),
							Vector3(0.11, tall, 0.11), tone)
		4:  # a washer with its porthole, soap boxes stacked beside
			var wx := x - (0.4 if wide else 0.0)
			_detail.box(Vector3(wx, deck + 0.34, 0.135), Vector3(0.62, 0.68, 0.13), CREAM)
			_disc(Vector3(wx, deck + 0.38, 0.206), 0.19, 0.01, METAL)
			_disc(Vector3(wx, deck + 0.38, 0.212), 0.14, 0.009, pane.darkened(0.3))
			_detail.box(Vector3(wx, deck + 0.64, 0.21), Vector3(0.5, 0.06, 0.06), METAL)
			if wide:
				for i in 3:
					_detail.box(Vector3(x + 0.5, deck + 0.09 + i * 0.18, 0.13),
							Vector3(0.26 - 0.04 * i, 0.18, 0.12), [trim, pane, GOLD][i])
		5:  # a pie on its stand over a stack of flat boxes
			var px := x - (0.4 if wide else 0.0)
			_detail.box(Vector3(px, deck + 0.17, 0.11), Vector3(0.1, 0.34, 0.07), TIMBER)
			_disc(Vector3(px, deck + 0.28, 0.165), 0.28, 0.025, pane)
			_disc(Vector3(px, deck + 0.28, 0.171), 0.22, 0.009, trim)
			if wide:
				for i in 4:
					_detail.box(Vector3(x + 0.5, deck + 0.05 + i * 0.1, 0.14),
							Vector3(0.44, 0.1, 0.14), CREAM.darkened(0.04 * (i % 2)))
		6:  # potted blooms on the deck and a raised board
			_shelf(x, deck + 0.4, w - 0.6, TIMBER)
			for tier in 2:
				var pots := 3 if w >= 1.7 else 2
				for i in pots:
					var bx := x + (i - (pots - 1) * 0.5) * (w - 0.9) / pots + 0.1 * tier
					var by := deck + tier * 0.42
					_detail.box(Vector3(bx, by + 0.07, 0.14), Vector3(0.15, 0.14, 0.13), BRICK)
					_detail.box(Vector3(bx, by + 0.19, 0.14), Vector3(0.17, 0.12, 0.14),
							Color("#4c923d"))
					_detail.box(Vector3(bx, by + 0.29, 0.14), Vector3(0.1, 0.09, 0.1),
							[pane, trim, GOLD][(i + tier) % 3])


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
	var stack := BRICK
	var chimney := Vector3(ridge * 0.62, top + .78, -0.52)
	_of(&"brick")
	_shell.box(chimney - Vector3.UP * 0.95, Vector3(0.86, 1.9, 0.74), stack)
	_shell.box(chimney, Vector3(1, 0.18, 0.91), stack.darkened(.3) if home else INK)
	chimneys.append(_shell.frame * (chimney + Vector3.UP * .09))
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
	_shell.frame = base
	_detail.frame = base
	return h + .006 + peak


func _hipped(half: float, depth: float, h: float, rise: float) -> float:
	var home := _kind in Grammar.HOMES
	var ridge := half - minf(half * 0.68, depth * 0.9)
	var base := _shell.frame
	_of(&"wood")
	_shell.box(Vector3(0, h + 0.066, 0), Vector3(half * 2, 0.12, depth * 2),
			_line if home else _roof.darkened(0.25))
	_of(&"shingle" if home else &"stone")   # the mansion is slated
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
	_of(_walls)
	return ridge


func _flat(w: float, h: float, d: float) -> void:
	# The tavern has its own raised shopfront at the roof's front edge.
	# Stop the slab and side caps behind it, keeping the rear lip in place.
	var inset := .06 if _kind in ["moes", "king-toots"] else 0.
	var depth := d + .2 - inset
	_of(&"asphalt")
	_shell.box(Vector3(0, h + 0.056, -inset*.5), Vector3(w + 0.2, 0.1, depth), _roof.darkened(0.17))
	_of(&"concrete")
	for side in [-1, 1]:
		var run := depth
		var cut := 0.0
		if _kind == "school-commons":
			# The school's own wall ends this roof on the west. Stop short of the classroom inside it.
			if side == -1:
				run = d*.5 - 1.5
			else:
				cut = .15
		_shell.box(Vector3(side * w / 2, h + 0.21, -inset*.5 - (depth-run)*.5), Vector3(0.24, 0.4, run), _roof)
		if side == 1 and _kind in ["moes", "king-toots", "kwik", "school", "plant"]:
			continue
		_shell.box(Vector3(cut * .5, h + 0.2, side * d / 2), Vector3(w + 0.26 - cut, 0.38, 0.22), _roof)
		_shell.box(Vector3(cut * .5, h + 0.45, side * d / 2), Vector3(w + 0.34 - cut, 0.14, 0.37), CREAM)
	var vent := Vector3(w * 0.25, h + 0.53, -d * 0.16)
	_of(&"metal")
	_shell.box(vent, Vector3(1.86, 0.97, 1.4), METAL)
	_shell.box(vent + Vector3.UP * 0.5, Vector3(2, 0.13, 1.53), METAL.lightened(0.32))
	for i in 6:
		_detail.panel(vent.x, vent.y + (i - 2.5) * 0.12, vent.z + 0.71, 1.57, 0.068, INK)
	for i in maxi(1, floori(d / 5)):
		var sky := Vector3(-w * 0.22, h + 0.17, d * 0.36 - i * 4.6)
		_shell.box(sky, Vector3(w * 0.28, 0.23, 1.57), METAL)
		_detail.box(sky + Vector3.UP * 0.14, Vector3(w * 0.28 - 0.17, 0.1, 1.4), Color("#93c9d8"))
	_of(&"plaster")
	if _kind in PLAIN:
		_roofscape(w, h, d)


# Water tanks, stair heads and flues give each plain flat roof its own
# skyline. Everything stands in the clear strips between the existing
# vent (x .25w, z -.16d), the skylights (x < -.08w) and the parapets.
func _roofscape(w: float, h: float, d: float) -> void:
	if d >= 5.5:
		var corner := Vector3(w / 2 - 0.95, h, -(d / 2 - 0.75))
		if _kind in ["shop", "apartment"] and _rng.randf() < 0.5:
			_of(&"brick")
			_shell.box(corner + Vector3.UP * 0.65, Vector3(0.5, 1.3, 0.5), BRICK)
			_shell.box(corner + Vector3.UP * 1.33, Vector3(0.62, 0.14, 0.62), INK)
		else:
			_of(&"metal")
			_shell.box(corner + Vector3.UP * 0.5, Vector3(0.16, 1.0, 0.16), METAL)
			_shell.box(corner + Vector3.UP * 0.1, Vector3(0.24, 0.2, 0.24), METAL.darkened(0.2))
			_shell.box(corner + Vector3.UP * 1.0, Vector3(0.26, 0.06, 0.26), INK)
		_of(&"plaster")
	if w >= 9 and d >= 7:
		# the stair head, its door facing the middle of the roof
		var at := Vector3(0.3, h, -d * 0.3)
		_shell.box(at + Vector3.UP * 1.0, Vector3(1.4, 2.1, 2.2), _wall.darkened(0.08))
		_shell.box(at + Vector3.UP * 2.12, Vector3(1.52, 0.12, 2.32), _roof)
		_of(&"wood")
		_shell.box(at + Vector3(0, 0.98, 1.13), Vector3(0.74, 1.86, 0.08), INK)
		_shell.box(at + Vector3(0, 0.96, 1.16), Vector3(0.62, 1.76, 0.06), _roof.lightened(0.19))
		_detail.box(at + Vector3(0.22, 0.98, 1.2), Vector3(0.06, 0.06, 0.08), GOLD)
	if w >= 9 and d >= 9 and (_kind != "shop" or _rng.randf() < 0.5):
		_tank(Vector3(w * 0.3, h, d * 0.28))


# A timber water tank on a steel stand, hooped, under a shallow cone lid.
func _tank(base: Vector3) -> void:
	_of(&"metal")
	for side in [-1, 1]:
		for leg in [-1, 1]:
			_shell.box(base + Vector3(side * 0.55, 0.45, leg * 0.55),
					Vector3(0.13, 0.9, 0.13), METAL)
	_of(&"wood")
	_shell.box(base + Vector3.UP * 0.92, Vector3(1.75, 0.1, 1.75), TIMBER.darkened(0.3))
	var floor_y := base + Vector3.UP * 0.95
	var top := base + Vector3.UP * 2.55
	var apex := base + Vector3.UP * 3.0
	var p := Vector3.BACK
	for i in 10:
		var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 10)
		var stave := TIMBER.darkened(0.07 * (i % 2))
		_shell.face(floor_y + p * 0.92, floor_y + q * 0.92, top + q * 0.92, stave, top + p * 0.92)
		for hoop in [1.25, 2.3]:
			var ring: Vector3 = base + Vector3.UP * hoop
			_shell.face(ring + p * 0.96, ring + q * 0.96,
					ring + q * 0.96 + Vector3.UP * 0.07, METAL, ring + p * 0.96 + Vector3.UP * 0.07)
		_shell.face(top + p * 1.04, top + q * 1.04, apex, _roof.darkened(0.1))
		_shell.face(top + q * 1.04, top + p * 1.04, top + p * 0.92, TIMBER.darkened(0.4),
				top + q * 0.92)
		p = q


func _drain(outlet: Vector3, h: float) -> void:
	_of(&"metal")
	var home := _kind in Grammar.HOMES
	var pipe := _line if home else METAL
	var width := (0.45 - outlet.x) * 2 + (2 * Grammar.VERGE - .06 if home else .3)
	if _kind == "school-commons":
		width -= .3   # it ends at the school's wall
	var toward := Vector3.BACK * signf(outlet.z)
	# The gutter hangs from the fascia, so it moves out as the eaves do.
	var out: Vector3 = toward * (Grammar.EAVE - .165) if home else Vector3.ZERO
	for side: float in [1.0, -1.0]:
		var z := side * (outlet.z + out.z)
		if z > 0 and _kind in ["moes", "king-toots", "kwik", "school", "plant"]:
			_shell.box(Vector3(0, h - 0.012, z-.155), Vector3(width, .10, .13), _roof)
			continue
		_shell.box(Vector3(0, h - 0.012, z), Vector3(width, 0.16, 0.17), pipe)
		_detail.box(Vector3(0, h + 0.055, z), Vector3(width + 0.02, 0.044, 0.19),
				pipe.lightened(.2 if home else .4))
	var tall := h - .4 if home else h
	if home:
		# An elbow brings the water back under the eave to the downspout.
		_bar(outlet + Vector3.UP * (tall - .02), outlet + out + Vector3.UP * (h - .07), .058, pipe)
	_shell.box(outlet + Vector3.UP * (tall / 2 + .06), Vector3(.123, tall - .12, .123), pipe)
	_detail.box(outlet + Vector3.UP * .135, Vector3(.151, .05, .151), pipe.lightened(.18))
	_collar(outlet)
	for y in [0.26, h * 0.49, tall - (.12 if home else .35)]:
		_detail.box(outlet + Vector3.UP * y, Vector3(0.162, 0.087, 0.164), pipe.darkened(.2) if home else INK)
		_detail.box(outlet + Vector3(0, y, -signf(outlet.z) * 0.14), Vector3(0.09, 0.06, 0.26), pipe)


# The downpipe stops just above a round iron collar in a splash ring, and the roof water goes on to the
# street underground. It comes out of the kerb (runoff/ironwork.gd).
func _collar(at: Vector3) -> void:
	const RINGS := [[.225, .004], [.205, .03], [.15, .03], [.135, .046], [.095, .046]]
	var tints: Array[Color] = [Color("#a49fa8"), Color("#c2bdc4"), INK, Color("#5d6073")]
	for i in 12:
		var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12)
		var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 12)
		for k in 4:
			var low: Vector3 = Vector3.UP * RINGS[k][1]
			var high: Vector3 = Vector3.UP * RINGS[k + 1][1]
			_detail.face(at + low + p * RINGS[k][0], at + low + q * RINGS[k][0], at + high + q * RINGS[k + 1][0],
					tints[k], at + high + p * RINGS[k + 1][0])
		# The hole is only a dark dish. Any deeper and the lawn would show inside it.
		_detail.face(at + Vector3.UP * .046 + p * .095, at + Vector3.UP * .046 + q * .095, at + Vector3.UP * .01, Color("#17141f"))


func _tower(center: Vector3) -> void:
	_of(&"concrete")
	var radii := [8.5, 8.5, 8.1, 6.51, 5.73, 5.62, 5.97, 6.64, 7.08, 7.08, 6.57, 6.22]
	var levels := [0, 2, 3, 11, 18, 24, 29, 35.8, 35.8, 36.6, 36.6, 31.3]
	for i in 32:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 32)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 32)
		for j in levels.size() - 1:
			var low: Vector3 = center + Vector3.UP * levels[j]
			var high: Vector3 = center + Vector3.UP * levels[j + 1]
			var color := Color("#9889a1")
			if j == 0 or j >= 9:
				color = INK
			elif j in [1, 7, 8]:
				color = _roof
			elif i % 4 == 0:
				color = color.darkened(0.07)
			_shell.face(low + a * radii[j], low + b * radii[j],
					high + b * radii[j + 1], color, high + a * radii[j + 1])
