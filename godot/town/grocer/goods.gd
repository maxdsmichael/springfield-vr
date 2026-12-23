extends Node3D
## What a hand can lift in the market: the sacks by the tills, one order on the belt,
## the front of each rack and the top of every fruit pile. All of it rests until someone comes in.

const Stock := preload("res://town/grocer/stock.gd")
const Sack := preload("res://town/grocer/sack.gd")
const Rack := preload("res://town/grocer/rack.gd")
const Pegs := preload("res://town/grocer/pegs.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const LANE := Vector3(-4.22, .941, -2.65)   # the belt of the front till
const NEXT := Vector3(0, 0, -2.59)
const CREAM := Color("fff2c4")
const GOLD := Color("ffbd45")
const BRICK := Color("b62e38")
const BLUE := Color("4a88c0")
const TEAL := Color("327270")
const INK := Color("251c30")
const RANGE := 34.0
# Loose fruit sits in the hollows between the pieces that stay in the crate.
const LOOSE := [Vector2i(1, 1), Vector2i(3, 1), Vector2i(4, 0), Vector2i(5, 1), Vector2i(2, 0)]

var items: Array[Carried] = []
var _paint: Material
var _doubles: Array[MeshInstance3D] = []
var _pegs: Array[Pegs] = []


func setup(lot: Dictionary, paint: Material) -> void:
	position = lot.entry
	_paint = paint
	_sacks()
	_order()
	_racks()
	_produce()
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = EYE
	var room := BoxShape3D.new()
	room.size = Vector3(lot.rect.size.x + 2., 5, lot.rect.size.y + 6.)
	var shape := CollisionShape3D.new()
	shape.shape = room
	shape.position = Vector3(0, 1.8, 2. - lot.rect.size.y * .5)
	near.add_child(shape)
	add_child(near)
	near.area_entered.connect(func(_eye: Area3D): _wake(true))
	near.area_exited.connect(func(_eye: Area3D): _wake(false))
	_wake(false)


# Anything lifted or knocked stays awake wherever it is carried, until a tidy.
func _wake(on: bool) -> void:
	for item in items:
		if item.body.freeze and item.holder == null and not item.broken:
			item.body.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	for row in _pegs:
		row.still()
		row.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED


# The opening shows the counter as it was laid out. Doubles stand in for whatever
# the player has moved, and the real things keep their places out of sight.
func film(on: bool) -> void:
	for double in _doubles:
		double.free()
	_doubles.clear()
	for row in _pegs:
		row.still()
		row.shown.assign(row.packets.map(func(p: Carried) -> Node3D: return p.looks))
	for item in items:
		var home: Transform3D = item.looks.get_meta(&"shelf")
		var moved := on and (item.broken or not item.looks.transform.is_equal_approx(home))
		item.looks.visible = not moved and not item.broken
		if is_instance_valid(item._shards):
			item._shards.visible = not on
		if moved:
			var double := MeshInstance3D.new()
			double.mesh = item.looks.mesh
			double.transform = home
			if item.has_place:
				double.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(double)
			_doubles.append(double)
			for row in _pegs:
				if item in row.packets:
					row.shown[row.packets.find(item)] = double


# x: where the camera is in the town.
func stir(x: float, t: float) -> void:
	for row in _pegs:
		row.stir(x - global_position.x, t)


func _loose(label: String, mesh: Mesh, at: Transform3D, info: Dictionary) -> Carried:
	var look := MeshInstance3D.new()
	look.name = label
	look.mesh = mesh
	look.transform = at
	look.visibility_range_end = RANGE
	look.set_meta(&"no_ink", true)
	look.set_meta(&"shelf", at)
	add_child(look)
	var item := Carried.make(look, self, info)
	items.append(item)
	return item


func _sacks() -> void:
	for i in 2:
		var size := Vector3(.262, .421 - i * .053, .296)
		var b := Sack.new()
		b.paper(Vector3.ZERO, size, Color("cf9a59") if i == 0 else Color("bd804b"),
				Vector3(.62, .34, .63), 7 + i * 5, .045 if i == 0 else 0.)
		b.label(TEAL)
		b.print_on("FRESH", .485, .125, .036, CREAM)
		b.bed(.262 if i == 0 else .222, [BRICK, TEAL, GOLD, BLUE] if i == 0 else [TEAL, CREAM, BLUE, GOLD])
		if i == 0:
			b.pack(-.042, .2, -.055, Vector3(-.1, .4, .08))
			b.loaf(.37, .031)
			b.stow(.8)
			b.pack(.034, .24, .034, Vector3(.06, 0, -.05))
			b.greens(.26, .054, 9)
			b.stow(1.)
			b.pack(.055, .2, -.07, Vector3(-.04, .3, -.05))
			b.packet(Vector3(.09, .245, .05), BRICK)
			b.stow(.5)
		else:
			b.pack(-.052, .16, -.03, Vector3(0, .35, .05))
			b.carton(Vector3(.076, .255, .076), BLUE)
			b.stow(.5)
			b.pack(.036, .15, -.05, Vector3(-.12, .2, -.08))
			b.loaf(.31, .033)
			b.stow(.8)
			# Two rest on the packets, one in the dip between them and one by the loaf.
			for apple: Array in [[Vector3(-.052, .222, .078), .5], [Vector3(.022, .222, .092), 2.1],
					[Vector3(-.012, .273, .062), 3.6], [Vector3(.078, .222, .04), 5.]]:
				b.pack(apple[0].x, apple[0].y, apple[0].z, Vector3(.24 * sin(apple[1]), apple[1], .24 * cos(apple[1])))
				b.fruit(1, .034, 14)
				b.stow(.9)
		var mesh := b.sack_mesh(_paint)
		for lane in 2:
			var turned := Basis(Vector3.UP, [.1, -.13, -.07, .16][i + lane * 2])
			var at := LANE + NEXT * lane + Vector3(1.72 + i * .312, 0, -.118 + i * .16)
			var item := _loose("Market sack %d" % (i + lane * 2), mesh, Transform3D(turned, at),
					{"material": "paper", "mass": 1.3, "swattable": true})
			# The hull would reach over the mouth to the end of the loaf.
			item.box = AABB(Vector3(-.5, 0, -.5) * size, size)
			var block := BoxShape3D.new()
			block.size = size + Vector3.UP * .016   # the high side of the worn mouth
			var shape := item.body.get_child(0) as CollisionShape3D
			shape.shape = block
			shape.position.y = block.size.y * .5
			# Upside down it lies on its groceries, not flush on the rim with them in the floor.
			for top in b.tops:
				var over := CollisionShape3D.new()
				over.shape = BoxShape3D.new()
				over.shape.size = top.size
				over.position = top.get_center()
				item.body.add_child(over)
			item.body.add_child(Sack.Give.new(item))


func _put(label: String, b: Stock, x: float, z: float, turned: float, info: Dictionary) -> Carried:
	info.swattable = true
	return _loose(label, b.mesh_with(_paint), Transform3D(Basis(Vector3.UP, turned), LANE + Vector3(x, 0, z)), info)


func _order() -> void:
	var b := Stock.new()
	b.packet(Vector3(.19, .252, .122), BLUE)
	b.panel(0, .202, .0615, .168, .061, GOLD)
	b.panel(0, .07, .0615, .151, .054, GOLD)
	b.lettering("OATS", Vector3(0, .202, .0625), .142, .038, BRICK)
	b.panel(0, .13, .0615, .1, .035, CREAM)
	b.box(Vector3(0, .2525, .012), Vector3(.182, .0015, .004), BLUE.darkened(.4))
	_put("Oats", b, -.269, .152, .03, {"material": "paper", "mass": .5})
	b = Stock.new()
	b.packet(Vector3(.307, .062, .112), CREAM, .008)
	b.lettering("ROLLS", Vector3(0, .032, .0566), .19, .042, BRICK)
	for i in 5:
		b.ball(Vector3((i - 2) * .058, .063, 0), Vector3(.032, .034, .049), Stock.CRUST.lightened(.12 * (i % 2)), 12, 7)
		b.ball(Vector3((i - 2) * .058, .092, 0), Vector3(.007, .007, .03), Stock.CRUMB, 8, 4)
	_put("Rolls", b, -.192, .338, -.04, {"material": "paper", "mass": .35})
	b = Stock.new()
	b.jar(.067, .21, Color("d99a4c"), CREAM)
	b.band(.045, .085, .0676, GOLD)
	b.band(.062, .012, .0682, BRICK)
	for i in 2:
		_put("Market jar %d" % i, b, -.081 + .353 * i, .193 + .045 * i, .2 + i, {"material": "plastic", "mass": .4})
	b = Stock.new()
	b.bottle(.073, .362, Color("205537"), BRICK)
	b.band(.064, .118, .0736, CREAM)
	b.wrapped("POP", .123, .0742, .1, .052, INK)
	var pop := _put("Pop bottle", b, .096, .239, 0, {"material": "glass", "mass": .8})
	pop.looks.set_meta(&"shard_colour", Color("205537"))


# The front packet on each peg and the front copy of each magazine. Rack.fill() has
# drawn the others.
func _racks() -> void:
	var bags := []
	for line in Rack.PEGS:
		var b := Rack.new()
		b.packet_of(line)
		bags.append(b.mesh_with(_paint))
	for lane in 2:
		var packets: Array[Carried] = []
		for i in Rack.PEGS:
			packets.append(_loose("Packet %d" % (i + lane * Rack.PEGS), bags[(i + lane * 2) % Rack.PEGS], Rack.hung(i, lane, 0),
					{"material": "paper", "mass": .12, "has_place": true, "swattable": true}))
		var row := Pegs.new()
		row.name = "Pegs %d" % lane
		add_child(row)
		row.setup(packets)
		_pegs.append(row)
		for i in 4:
			var b := Rack.new()
			b.magazine(i + lane * 4)
			_loose("Magazine %d" % (i + lane * 4), b.mesh_with(_paint), Rack.stood(i, lane, 0),
					{"material": "paper", "mass": .16, "has_place": true, "swattable": true})
	for item in items:
		if item.has_place:
			item.place_sound = "paper_rustle"
			_shade(item, false)
			item.taken.connect(_shade.bind(item, true).unbind(1))
			item.hit.connect(_shade.bind(item, true).unbind(3))
			item.put_back.connect(_shade.bind(item, false))


# The rack shades what is on it. A thing needs a shadow of its own only away from there.
func _shade(item: Carried, on: bool) -> void:
	item.looks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Once a tidy has sent everything home.
func tidied() -> void:
	for item in items:
		if item.has_place and item.body.freeze and item.holder == null:
			_shade(item, false)


# Two layers per crate. Only part of the upper one is loose, enough for a hand to
# find something ripe anywhere along the stand.
func _produce() -> void:
	var stand := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(7.29, 0, -4.5))
	var meshes: Array[Mesh] = []
	var piles: Array[Array] = []
	for kind in Stock.FRUIT.size():
		var b := Stock.new()
		b.fruit(kind, .041, 12)
		meshes.append(b.mesh_with(_paint))
		piles.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for col in 6:
		for row in 2:
			var kind := (col + row * 2) % 6
			var foot := Vector3((col - 2.5) * .698, .745 + .136 * row, .226 - .439 * row)
			for layer in 2:
				var wide := 7 - layer
				var deep := 4 - layer
				for i in wide:
					for j in deep:
						var spot := Vector3((i - (wide - 1) * .5) * .088, .008 + .062 * layer, (j - (deep - 1) * .5) * .088)
						spot += Vector3(rng.randf_range(-.004, .004), 0, rng.randf_range(-.004, .004))
						# Pears stand on end, so nest their second layer a little lower.
						var tip := .3 if layer == 1 else .16
						var turned := Basis.from_euler(Vector3(rng.randf_range(-tip, tip), rng.randf() * TAU, rng.randf_range(-tip, tip)))
						var at := stand * Transform3D(turned.scaled(Vector3.ONE * rng.randf_range(.95, 1.04)), foot + spot)
						if layer == 1 and LOOSE.has(Vector2i(i, j)):
							at.basis = at.basis.orthonormalized()
							var item := _loose("%s %d-%d" % [Stock.FRUIT[kind].capitalize(), col * 2 + row, i],
									meshes[kind], at, {"material": "rubber", "mass": .16})
							item.body.physics_material_override.bounce = .22   # firm flesh, not a ball
						else:
							piles[kind].append(at)
	for kind in piles.size():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[kind]
		many.instance_count = piles[kind].size()
		for i in piles[kind].size():
			many.set_instance_transform(i, piles[kind][i])
		var pile := MultiMeshInstance3D.new()
		pile.name = "Piled " + Stock.FRUIT[kind] + " " + str(kind)
		pile.multimesh = many
		pile.visibility_range_end = RANGE
		pile.set_meta(&"no_ink", true)
		add_child(pile)
